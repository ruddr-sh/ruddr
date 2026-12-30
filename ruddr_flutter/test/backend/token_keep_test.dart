import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/linux_keyring.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

import '../support/iroh.dart' show until;
import '../support/secret_service.dart';

/// The phone's keychain (S269; A314): its token, and the PC it paired with
/// on the Wi-Fi kept with it as one entry, so that neither is ever read
/// without the other. Each keychain is a map of entries, read again as the
/// next start reads it.
void main() {
  const studio = PairedPc(
    addresses: ['192.168.1.23', '100.101.102.103'],
    port: 8744,
    key: '3f9ac21e7b04d5a8e61f2c93b8d047ae5c19f6b2a83d40e7c5b91f28d6a4e03b',
    name: 'Studio-PC',
  );
  const office = PairedPc(
    addresses: ['192.168.1.40'],
    port: 8744,
    key: '56bdc54a6bdd5c69ac597527a47eac2b0f24317965d3b9c2e2a73b964a36c362',
    name: 'Office-PC',
  );

  test(
    'Given the keychain keeping "old-token" with Studio-PC, '
    'when the phone keeps "new-token" with Office-PC and the keychain fails after its first write, '
    'then nothing fails, and on its next start it reads "new-token" with Office-PC.',
    () async {
      final entries = <String, String>{};
      await KeychainTokens(_Entries(entries)).writePaired('old-token', studio);

      Object? failed;
      try {
        await KeychainTokens(
          _Entries(entries, stopsAfter: 1),
        ).writePaired('new-token', office);
      } on _Stopped catch (stopped) {
        failed = stopped;
      }
      final restarted = KeychainTokens(_Entries(entries));
      final kept = (await restarted.read(), await restarted.readPc());

      expect(
        (failed: failed, kept: kept),
        (failed: null, kept: ('new-token', office)),
      );
    },
  );

  test(
    'Given the keychain keeping "old-token" alone, as a phone paired at its build\'s address before A314, '
    'when the phone starts, '
    'then it reads "old-token" and no PC.',
    () async {
      final entries = {'ruddr.pairing.token': 'old-token'};

      final keep = KeychainTokens(_Entries(entries));
      final kept = (await keep.read(), await keep.readPc());

      expect(kept, ('old-token', null));
    },
  );

  test('Given the keychain keeping "old-token" with Studio-PC, '
      'when its push\'s code pairs the phone again with "new-token", '
      'then it reads "new-token" with Studio-PC.', () async {
    final entries = <String, String>{};
    await KeychainTokens(_Entries(entries)).writePaired('old-token', studio);

    await KeychainTokens(_Entries(entries)).write('new-token');
    final keep = KeychainTokens(_Entries(entries));
    final kept = (await keep.read(), await keep.readPc());

    expect(kept, ('new-token', studio));
  });

  test(
    'Given the keychain keeping "old-token" with Studio-PC, '
    'when the server no longer takes its token, '
    'then it reads no token, and Studio-PC still, where a pushed code pairs it again.',
    () async {
      final entries = <String, String>{};
      await KeychainTokens(_Entries(entries)).writePaired('old-token', studio);

      await KeychainTokens(_Entries(entries)).clear();
      final keep = KeychainTokens(_Entries(entries));
      final kept = (await keep.read(), await keep.readPc());

      expect(kept, (null, studio));
    },
  );

  test('Given the keychain keeping Studio-PC, its token forgotten by a reset, '
      'when its push\'s code pairs the phone again with "new-token", '
      'then it reads "new-token" with Studio-PC.', () async {
    final entries = <String, String>{};
    await KeychainTokens(_Entries(entries)).writePaired('old-token', studio);
    await KeychainTokens(_Entries(entries)).clear();

    await KeychainTokens(_Entries(entries)).write('new-token');
    final keep = KeychainTokens(_Entries(entries));
    final kept = (await keep.read(), await keep.readPc());

    expect(kept, ('new-token', studio));
  });

  test(
    'Given the keychain keeping Studio-PC, its token forgotten by a reset, owing Google its forgetting, '
    'when its push\'s code pairs the phone again with "new-token", '
    'then on its next start it owes Google no forgetting (L497).',
    () async {
      final entries = <String, String>{};
      await KeychainTokens(_Entries(entries)).writePaired('old-token', studio);
      await KeychainTokens(_Entries(entries)).oweForgetting(true);
      await KeychainTokens(_Entries(entries)).clear();

      await KeychainTokens(_Entries(entries)).write('new-token');
      final owed = await KeychainTokens(_Entries(entries)).owesForgetting();

      expect(owed, isFalse);
    },
  );

  test(
    'Given the keychain keeping Studio-PC, its token forgotten by a reset, owing Google its forgetting, '
    'when the phone pairs with Office-PC on the Wi-Fi with "new-token", '
    'then on its next start it owes Google no forgetting (L497).',
    () async {
      final entries = <String, String>{};
      await KeychainTokens(_Entries(entries)).writePaired('old-token', studio);
      await KeychainTokens(_Entries(entries)).oweForgetting(true);
      await KeychainTokens(_Entries(entries)).clear();

      await KeychainTokens(_Entries(entries)).writePaired('new-token', office);
      final owed = await KeychainTokens(_Entries(entries)).owesForgetting();

      expect(owed, isFalse);
    },
  );

  test(
    'Given the keychain keeping "old-token" with Studio-PC as A314 wrote it, with no EndpointId, '
    'when the phone starts, '
    'then it reads "old-token" with Studio-PC, and no EndpointId.',
    () async {
      final entries = {
        'ruddr.pairing.pc': jsonEncode({
          'token': 'old-token',
          'pc': {
            'addresses': ['192.168.1.23', '100.101.102.103'],
            'port': 8744,
            'key':
                '3f9ac21e7b04d5a8e61f2c93b8d047ae5c19f6b2a83d40e7c5b91f28d6a4e03b',
            'name': 'Studio-PC',
          },
        }),
      };

      final keep = KeychainTokens(_Entries(entries));
      final kept = (await keep.read(), await keep.readPc());

      expect(kept, ('old-token', studio));
    },
  );

  test(
    'Given the phone paired with Studio-PC as "new-token", its server\'s EndpointId 11qYAYKx… with it, '
    'when the phone restarts, '
    'then it reads Studio-PC with that EndpointId.',
    () async {
      final entries = <String, String>{};
      await KeychainTokens(_Entries(entries)).writePaired(
        'new-token',
        studio.reaching('11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo'),
      );

      final pc = await KeychainTokens(_Entries(entries)).readPc();

      expect(pc?.endpointId, '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo');
    },
  );

  test('Given a keychain that keeps no key of the phone\'s, '
      'when the phone asks for its key, and again after a restart, '
      'then it is given the same key both times.', () async {
    final entries = <String, String>{};

    final first = await KeychainTokens(_Entries(entries)).phoneKey();
    final restarted = await KeychainTokens(_Entries(entries)).phoneKey();

    expect(restarted, first);
  });

  test('Given a keychain that keeps no key of the phone\'s, '
      'when two claims ask for the phone\'s key at once, '
      'then both are given the key a restart reads.', () async {
    final entries = <String, String>{};
    final keep = KeychainTokens(_Entries(entries));

    final both = await Future.wait([keep.phoneKey(), keep.phoneKey()]);
    final restarted = await KeychainTokens(_Entries(entries)).phoneKey();

    expect(both, [restarted, restarted]);
  });

  test(
    'Given the keychain keeping the phone\'s key, and "old-token" with Studio-PC, '
    'when the server no longer takes its token, and the phone pairs with Office-PC as "new-token", '
    'then after a restart it is given the same key.',
    () async {
      final entries = <String, String>{};
      final kept = await KeychainTokens(_Entries(entries)).phoneKey();
      await KeychainTokens(_Entries(entries)).writePaired('old-token', studio);

      await KeychainTokens(_Entries(entries)).clear();
      await KeychainTokens(_Entries(entries)).writePaired('new-token', office);
      final restarted = await KeychainTokens(_Entries(entries)).phoneKey();

      expect(restarted, kept);
    },
  );

  test('Given the phone keeping 192.168.1.20 as its last way to its PC, '
      'when the phone restarts and asks which it was, '
      'then it is given 192.168.1.20 (A616).', () async {
    final entries = <String, String>{};
    await KeychainTokens(_Entries(entries)).keepLastWay('192.168.1.20');

    final last = await KeychainTokens(_Entries(entries)).lastWay();

    expect(last, '192.168.1.20');
  });

  test(
    'Given the phone keeping where Anywhere reached the server 11qYAYKx…, its relay https://relay.example/ and its direct address 203.0.113.7:41641, '
    'when the phone restarts and asks where that server stands, '
    'then it is given that relay and that direct address.',
    () async {
      final entries = <String, String>{};
      await KeychainTokens(_Entries(entries)).keepAnywhereAt(
        '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
        (relays: ['https://relay.example/'], directs: ['203.0.113.7:41641']),
      );

      final at = await KeychainTokens(
        _Entries(entries),
      ).anywhereAt('11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo');

      expect(
        [at?.relays, at?.directs],
        [
          ['https://relay.example/'],
          ['203.0.113.7:41641'],
        ],
      );
    },
  );

  test('Given the phone keeping where Anywhere reached the server 11qYAYKx…, '
      'when the phone asks where another server stands, 22rZBZLy…, '
      'then it is given none.', () async {
    final entries = <String, String>{};
    await KeychainTokens(_Entries(entries)).keepAnywhereAt(
      '11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo',
      (relays: ['https://relay.example/'], directs: ['203.0.113.7:41641']),
    );

    final at = await KeychainTokens(
      _Entries(entries),
    ).anywhereAt('22rZBZLyDsgWT_8UzXRIPh8idwQbqjNmsxJbbQdIVSp');

    expect(at, isNull);
  });

  test(
    'Given the keychain keeping where Anywhere reached the server 11qYAYKx… as text that is not JSON, '
    'when the phone asks where that server stands, '
    'then it is given none.',
    () async {
      final entries = {
        'ruddr.anywhere.at':
            '{"server":"11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo","rel',
      };

      final at = await KeychainTokens(
        _Entries(entries),
      ).anywhereAt('11qYAYKxCrfVS_7TyWQHOg7hcvPapiMlrwIaaPcHURo');

      expect(at, isNull);
    },
  );

  // A Linux desktop's keyring, or the file that stands in for it (A537).
  group(
    'Given a Linux desktop with no keyring that opens, and nothing kept,',
    () {
      late File file;
      late _Keyring keyring;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('ruddr-keep.');
        addTearDown(() => folder.delete(recursive: true));
        file = File('${folder.path}/ruddr/pairing.json');
        keyring = _Keyring({}, opens: false);
      });

      group('when the app is paired with "token-1",', () {
        late String? again;
        late String mode;
        late int asked;

        setUp(() async {
          final keep = KeychainTokens.onLinux(file, keyring);
          await keep.read();
          await keep.write('token-1');
          await keep.tell();
          asked = keyring.asked;
          again = await KeychainTokens.onLinux(file, keyring).read();
          mode = file.statSync().modeString();
        });

        test('then its next start reads "token-1".', () {
          expect(again, 'token-1');
        });

        test('then you alone can read the file that keeps it.', () {
          expect(mode, 'rw-------');
        });

        test('then the keyring was asked once in that run.', () {
          expect(asked, 1);
        });
      });

      test(
        'when the app is paired with "token-1", and its server takes it no more, then its next start reads no token.',
        () async {
          final keep = KeychainTokens.onLinux(file, keyring);
          await keep.write('token-1');

          await keep.clear();
          final again = await KeychainTokens.onLinux(file, keyring).read();

          expect(again, isNull);
        },
      );
    },
  );

  group(
    'Given a Linux desktop whose keyring keeps "old-token" and was left locked, and the app paired meanwhile with "new-token", which the file keeps,',
    () {
      late File file;
      late _Keyring keyring;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('ruddr-keep.');
        addTearDown(() => folder.delete(recursive: true));
        file = File('${folder.path}/ruddr/pairing.json');
        keyring = _Keyring({'ruddr.pairing.token': 'old-token'}, opens: false);
        await KeychainTokens.onLinux(file, keyring).write('new-token');
      });

      test(
        'when the app starts again, and the keyring is left locked again, then it reads "new-token".',
        () async {
          final kept = await KeychainTokens.onLinux(file, keyring).read();

          expect(kept, 'new-token');
        },
      );

      group('when the app starts again, and the keyring is opened,', () {
        late String? kept;

        setUp(() async {
          keyring.opens = true;
          kept = await KeychainTokens.onLinux(file, keyring).read();
          await until(() => !file.existsSync(), what: 'the file to go');
        });

        test('then it reads "new-token".', () {
          expect(kept, 'new-token');
        });

        test('then the keyring keeps "new-token".', () {
          expect(keyring.entries['ruddr.pairing.token'], 'new-token');
        });

        test('then the file is gone.', () {
          expect(file.existsSync(), isFalse);
        });
      });
    },
  );

  group(
    'Given a Linux desktop whose keyring keeps "old-token", locked, and whose file keeps "new-token" and the app\'s note key "note-key",',
    () {
      late File file;
      late SecretService desktop;
      late KeychainTokens keep;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('ruddr-keep.');
        addTearDown(() => folder.delete(recursive: true));
        file = File('${folder.path}/pairing.json')
          ..writeAsStringSync(
            jsonEncode({
              'ruddr.pairing.token': 'new-token',
              'ruddr.note.key': 'note-key',
            }),
          );
        desktop = await SecretService.start(
          locked: true,
          entries: {'ruddr.pairing.token': 'old-token'},
        );
        keep = KeychainTokens.onLinux(
          file,
          LinuxKeyring(session: desktop.session),
        );
      });

      test(
        'when the app starts, and the keyring asks for its password, '
        'then the app reads "new-token" while the question stands.',
        () async {
          final read = await keep.read().timeout(
            const Duration(seconds: 5),
            onTimeout: () => 'nothing before the answer',
          );
          await until(() => desktop.asked == 1, what: 'the keyring to ask');

          expect(
            (read: read, asks: keep.asks.value),
            (read: 'new-token', asks: true),
          );
        },
      );

      test(
        'when the app starts, is paired with "newer-token" as the keyring asks for its password, and you give it, '
        'then the keyring keeps "newer-token" and "note-key".',
        () async {
          unawaited(keep.read());
          await until(() => desktop.asked == 1, what: 'the keyring to ask');
          await keep.write('newer-token').timeout(const Duration(seconds: 5));
          await desktop.answers();
          await until(() => !file.existsSync(), what: 'the file to go');

          expect(desktop.kept, {
            'ruddr.pairing.token': 'newer-token',
            'ruddr.note.key': 'note-key',
          });
        },
      );

      test(
        'when the app starts, its server takes its token no more as the keyring asks for its password, and you give it, '
        'then the keyring keeps "note-key" alone.',
        () async {
          unawaited(keep.read());
          await until(() => desktop.asked == 1, what: 'the keyring to ask');
          await keep.clear().timeout(const Duration(seconds: 5));
          await desktop.answers();
          await until(() => !file.existsSync(), what: 'the file to go');

          expect(desktop.kept, {'ruddr.note.key': 'note-key'});
        },
      );
    },
  );

  test('Given a Linux desktop whose keyring opens, '
      'when the app is paired with "token-1", '
      'then the keyring keeps it, and no file does.', () async {
    final folder = await Directory.systemTemp.createTemp('ruddr-keep.');
    addTearDown(() => folder.delete(recursive: true));
    final file = File('${folder.path}/ruddr/pairing.json');
    final keyring = _Keyring({});

    await KeychainTokens.onLinux(file, keyring).write('token-1');

    expect(
      (keyring.entries['ruddr.pairing.token'], file.existsSync()),
      ('token-1', false),
    );
  });

  test(
    'Given a Linux desktop whose keyring opens, '
    'when the app is paired with "token-1", and the keyring refuses to keep it, as a new one whose password you cancel, '
    'then its next start reads "token-1", the keyring left locked.',
    () async {
      final folder = await Directory.systemTemp.createTemp('ruddr-keep.');
      addTearDown(() => folder.delete(recursive: true));
      final file = File('${folder.path}/ruddr/pairing.json');
      final keyring = _Keyring({});
      final keep = KeychainTokens.onLinux(file, keyring);
      await keep.read();

      keyring.opens = false;
      await keep.write('token-1');
      final again = await KeychainTokens.onLinux(file, keyring).read();

      expect(again, 'token-1');
    },
  );
}

/// A keychain whose [entries] the test holds: each write and delete is
/// one, and once [stopsAfter] of them are done, the next stops, as a phone
/// killed between them.
final class _Entries extends FlutterSecureStorage {
  _Entries(this.entries, {this.stopsAfter});

  final Map<String, String> entries;
  final int? stopsAfter;
  var _done = 0;

  void _one() {
    if (stopsAfter case final stops? when _done >= stops) throw _Stopped();
    _done++;
  }

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => entries[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _one();
    if (value == null) {
      entries.remove(key);
    } else {
      entries[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _one();
    entries.remove(key);
  }
}

/// A Linux desktop's keyring over [entries], which fails each ask while it
/// doesn't [opens], as one left locked does, or none at all, and counts how
/// often it was [asked].
final class _Keyring implements KeptEntries {
  _Keyring(this.entries, {this.opens = true});

  final Map<String, String> entries;
  bool opens;
  var asked = 0;

  void _ask() {
    asked++;
    if (!opens) throw const KeyringClosed('it stayed locked');
  }

  @override
  final ValueNotifier<bool> asks = ValueNotifier(false);

  @override
  Future<String?> read({required String key, IOSOptions? iOptions}) async {
    _ask();
    return entries[key];
  }

  @override
  Future<void> write({
    required String key,
    required String value,
    IOSOptions? iOptions,
  }) async {
    _ask();
    entries[key] = value;
  }

  @override
  Future<void> delete({required String key}) async {
    _ask();
    entries.remove(key);
  }
}

/// What a keychain that stopped throws.
final class _Stopped implements Exception {}
