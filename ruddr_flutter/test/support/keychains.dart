import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:ruddr_client/push_note.dart';
import 'package:ruddr_flutter/src/backend/phone_key.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/asleep.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

/// A keychain that holds [token] at first, whose reads, while
/// [holdingReads], answer what they read only once the test completes
/// their [heldReads] completer, and whose writes, while [holdingWrites],
/// keep the token only once it completes their [heldWrites] one: a slow
/// keychain's (S269), with [pc] kept with its token, when given. While
/// [holdingClears], a token's clear never ends,
/// as in an app that stops before its keychain forgot the token. While
/// [failsAnywhereKeeps], keeping where Anywhere's server stands fails.
/// While [refuses], it fails whatever it's asked of the token, as one
/// that's locked, or that isn't there (A537).
final class SlowKeychain implements TokenKeep {
  SlowKeychain([String? token, PairedPc? pc]) : _kept = MemoryTokens(token, pc);

  final MemoryTokens _kept;

  /// Whether it asks you something before it answers, as the test has it.
  @override
  final ValueNotifier<bool> asks = ValueNotifier(false);

  /// Whether it fails whatever it's asked of the token.
  var refuses = false;

  void _opens() {
    if (refuses) throw PlatformException(code: 'KeyringLocked');
  }

  /// Whether reads wait for the test.
  var holdingReads = false;

  /// Each read held, in order.
  final heldReads = <Completer<void>>[];

  /// Whether writes wait for the test.
  var holdingWrites = false;

  /// Each write held, in order.
  final heldWrites = <Completer<void>>[];

  @override
  Future<String?> read() async {
    _opens();
    final now = await _kept.read();
    if (!holdingReads) return now;
    final release = Completer<void>();
    heldReads.add(release);
    await release.future;
    return now;
  }

  @override
  Future<void> write(String token) async {
    _opens();
    if (holdingWrites) {
      final release = Completer<void>();
      heldWrites.add(release);
      await release.future;
    }
    await _kept.write(token);
  }

  @override
  Future<void> writePaired(String token, PairedPc pc) async {
    _opens();
    if (holdingWrites) {
      final release = Completer<void>();
      heldWrites.add(release);
      await release.future;
    }
    await _kept.writePaired(token, pc);
  }

  /// Whether clears never end.
  var holdingClears = false;

  /// How many clears were asked.
  var clears = 0;

  @override
  Future<void> clear() async {
    _opens();
    clears++;
    return holdingClears ? Completer<void>().future : _kept.clear();
  }

  @override
  Future<bool> told() => _kept.told();

  @override
  Future<void> tell() async {
    _opens();
    await _kept.tell();
  }

  @override
  Future<PairedPc?> readPc() => _kept.readPc();

  @override
  Future<void> writePc(PairedPc pc) => _kept.writePc(pc);

  @override
  Future<NoteKeyPair> noteKey() => _kept.noteKey();

  @override
  Future<NoteKeyPair?> keptNoteKey() => _kept.keptNoteKey();

  @override
  Future<PhoneKey> phoneKey() => _kept.phoneKey();

  @override
  Future<AnywhereAt?> anywhereAt(String server) => _kept.anywhereAt(server);

  /// Whether keeping where Anywhere's server stands fails, as a keychain
  /// that can't write does.
  var failsAnywhereKeeps = false;

  @override
  Future<void> keepAnywhereAt(String server, AnywhereAt at) async {
    if (failsAnywhereKeeps) throw StateError('the keychain can\'t write');
    await _kept.keepAnywhereAt(server, at);
  }

  @override
  Future<Uint8List> copyKey() => _kept.copyKey();

  @override
  Future<void> forgetCopyKey() => _kept.forgetCopyKey();

  @override
  Future<String?> lastWay() => _kept.lastWay();

  @override
  Future<void> keepLastWay(String host) => _kept.keepLastWay(host);

  @override
  Future<ComputerAsleep?> asleepWord() => _kept.asleepWord();

  @override
  Future<void> keepAsleepWord(ComputerAsleep word) =>
      _kept.keepAsleepWord(word);

  @override
  Future<DateTime?> asleepWordsOver() => _kept.asleepWordsOver();

  @override
  Future<void> keepAsleepWordsOver(DateTime until) =>
      _kept.keepAsleepWordsOver(until);

  @override
  Future<bool> owesForgetting() => _kept.owesForgetting();

  @override
  Future<void> oweForgetting(bool owed) => _kept.oweForgetting(owed);
}

/// An iPhone's keychain: while the phone is [locked], it neither reads nor
/// writes an entry kept for the unlocked phone alone, as the plugin keeps one
/// unless it's told otherwise.
final class IPhoneKeychain extends FlutterSecureStorage {
  IPhoneKeychain();

  /// Whether the phone is locked, unlocked before since it started.
  var locked = false;

  final _entries =
      <String, ({String value, KeychainAccessibility? accessibility})>{};

  void _opens(KeychainAccessibility? kept) {
    const whileLocked = {
      KeychainAccessibility.first_unlock,
      KeychainAccessibility.first_unlock_this_device,
    };
    if (locked && !whileLocked.contains(kept)) {
      throw PlatformException(code: 'errSecInteractionNotAllowed');
    }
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
  }) async {
    final entry = _entries[key];
    if (entry == null) return null;
    _opens(entry.accessibility);
    return entry.value;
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
    final accessibility = (iOptions ?? this.iOptions).accessibility;
    _opens(accessibility);
    if (value == null) {
      _entries.remove(key);
    } else {
      _entries[key] = (value: value, accessibility: accessibility);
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
  }) async => _entries.remove(key);
}

/// The phone's key whose 32 bytes [seed] names in hex, as RFC 8032's test
/// keys are written (A331).
Future<PhoneKey> phoneKeyOf(String seed) => PhoneKey.of([
  for (var at = 0; at < seed.length; at += 2)
    int.parse(seed.substring(at, at + 2), radix: 16),
]);
