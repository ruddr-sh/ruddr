import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';

// The key a phone seals its chats and its pictures with (A619) is made once,
// whoever asks for it first: what another key sealed can't be opened at the
// next start.

/// A device's keychain, empty at first, whose every step takes a turn of the
/// event loop, as the phone's own does.
final class _Keychain extends FlutterSecureStorage {
  final held = <String, String>{};

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    final value = held[key];
    await Future<void>(() {});
    return value;
  }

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
    await Future<void>(() {});
    held[key] = value!;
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
    await Future<void>(() {});
    held.remove(key);
  }
}

void main() {
  late _Keychain keychain;

  setUp(() => keychain = _Keychain());

  test('Given a phone just paired, with no key in its keychain, '
      'when its first chats and its first picture ask for the key at once, '
      'then both are given the one that its next start reads.', () async {
    final keep = KeychainTokens(keychain);

    final [chats, picture] = await Future.wait([
      keep.copyKey(),
      keep.copyKey(),
    ]);
    final next = await KeychainTokens(keychain).copyKey();

    expect([chats, picture], everyElement(orderedEquals(next)));
  });

  test('Given a phone just paired, with no key in its keychain, '
      'when its first chats ask for the key and its pairing ends meanwhile, '
      'then no key is left there.', () async {
    final keep = KeychainTokens(keychain);

    await Future.wait([keep.copyKey(), keep.forgetCopyKey()]);

    expect(keychain.held, isEmpty);
  });
}
