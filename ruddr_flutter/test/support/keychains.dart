import 'dart:async';

import 'package:ruddr_client/push_note.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/phone_pairing.dart';

/// A keychain that holds [token] at first, whose reads, while
/// [holdingReads], answer what they read only once the test completes
/// their [heldReads] completer, and whose writes, while [holdingWrites],
/// keep the token only once it completes their [heldWrites] one: a slow
/// keychain's (S269).
final class SlowKeychain implements TokenKeep {
  SlowKeychain([String? token]) : _kept = MemoryTokens(token);

  final MemoryTokens _kept;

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
    final now = await _kept.read();
    if (!holdingReads) return now;
    final release = Completer<void>();
    heldReads.add(release);
    await release.future;
    return now;
  }

  @override
  Future<void> write(String token) async {
    if (holdingWrites) {
      final release = Completer<void>();
      heldWrites.add(release);
      await release.future;
    }
    await _kept.write(token);
  }

  @override
  Future<void> writePaired(String token, PairedPc pc) async {
    if (holdingWrites) {
      final release = Completer<void>();
      heldWrites.add(release);
      await release.future;
    }
    await _kept.writePaired(token, pc);
  }

  @override
  Future<void> clear() => _kept.clear();

  @override
  Future<bool> told() => _kept.told();

  @override
  Future<void> tell() => _kept.tell();

  @override
  Future<PairedPc?> readPc() => _kept.readPc();

  @override
  Future<void> writePc(PairedPc pc) => _kept.writePc(pc);

  @override
  Future<NoteKeyPair> noteKey() => _kept.noteKey();

  @override
  Future<NoteKeyPair?> keptNoteKey() => _kept.keptNoteKey();
}
