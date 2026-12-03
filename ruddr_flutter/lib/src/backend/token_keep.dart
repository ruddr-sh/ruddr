import 'dart:async';
import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Where this app keeps the token it was given at pairing (S269;
/// platform.md, *Answering as you*), and whether you were told it paired.
abstract interface class TokenKeep {
  /// The token kept; none before this app paired.
  Future<String?> read();

  /// Keeps [token], a new pairing's, which you weren't told of yet.
  Future<void> write(String token);

  /// Forgets the token: the server no longer takes it.
  Future<void> clear();

  /// Whether you were told this app paired since its token was kept.
  Future<bool> told();

  /// Notes that you were told this app paired.
  Future<void> tell();
}

/// The token in this device's own keychain, through flutter_secure_storage:
/// Android's Keystore, the Mac's Keychain, Windows' Credential Manager and
/// Linux's Secret Service. No agent is given it, and the server keeps its
/// hash alone.
final class KeychainTokens implements TokenKeep {
  KeychainTokens([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            // The login keychain, which needs no entitlement an unsigned
            // build lacks: another app asks you before it reads it.
            mOptions: MacOsOptions(usesDataProtectionKeychain: false),
          );

  final FlutterSecureStorage _storage;

  static const _token = 'ruddr.pairing.token';
  static const _told = 'ruddr.pairing.told';

  @override
  Future<String?> read() => _storage.read(key: _token);

  @override
  Future<void> write(String token) async {
    await _storage.delete(key: _told);
    await _storage.write(key: _token, value: token);
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _token);
    await _storage.delete(key: _told);
  }

  @override
  Future<bool> told() async => await _storage.read(key: _told) != null;

  @override
  Future<void> tell() => _storage.write(key: _told, value: '1');
}

/// A token kept in memory alone, for a test.
final class MemoryTokens implements TokenKeep {
  MemoryTokens([this._token]);

  String? _token;
  var _told = false;

  @override
  Future<String?> read() async => _token;

  @override
  Future<void> write(String token) async {
    _token = token;
    _told = false;
  }

  @override
  Future<void> clear() async {
    _token = null;
    _told = false;
  }

  @override
  Future<bool> told() async => _told;

  @override
  Future<void> tell() async => _told = true;
}

/// A token kept behind the app in front (S269), as the phone's push handler
/// keeps the one its pushed code paired it with, on an isolate of its own:
/// told to the app in front, which reads its keychain only as it starts and
/// as its watch says.
abstract final class KeptBehind {
  /// The name the app in front hears it under.
  static const portName = 'ruddr.pairing.kept';

  /// Tells the app in front, while it runs, that a token was kept: once
  /// it's written.
  static void tell() =>
      IsolateNameServer.lookupPortByName(portName)?.send(null);

  /// What [tell] says, in the app in front, from the moment it's listened
  /// to until it's cancelled.
  static Stream<void> heard() {
    ReceivePort? port;
    late final StreamController<void> out;
    out = StreamController<void>(
      onListen: () {
        final listening = port = ReceivePort();
        IsolateNameServer.removePortNameMapping(portName);
        IsolateNameServer.registerPortWithName(listening.sendPort, portName);
        listening.listen((_) => out.add(null));
      },
      onCancel: () {
        final listening = port;
        if (listening == null) return;
        // A later listener's name stays its own.
        if (IsolateNameServer.lookupPortByName(portName) ==
            listening.sendPort) {
          IsolateNameServer.removePortNameMapping(portName);
        }
        listening.close();
      },
    );
    return out.stream;
  }
}
