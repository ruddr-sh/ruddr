import 'dart:ffi';

import 'package:ffi/ffi.dart';

import 'pc_presence.dart';

/// A Mac's own presence, read through dart:ffi, as [WindowsPresence] reads
/// Windows': Core Graphics' seconds since the last input, and the session's
/// lock. macOS asks for no permission for either (A405's probe on
/// macOS 27.0.1).
final class MacPresence implements PcPresence {
  MacPresence();

  static const _frameworks = '/System/Library/Frameworks';

  final _graphics = DynamicLibrary.open(
    '$_frameworks/CoreGraphics.framework/CoreGraphics',
  );
  final _foundation = DynamicLibrary.open(
    '$_frameworks/CoreFoundation.framework/CoreFoundation',
  );

  late final _secondsSince = _graphics
      .lookupFunction<
        Double Function(Int32, Uint32),
        double Function(int, int)
      >('CGEventSourceSecondsSinceLastEventType');
  late final _copySession = _graphics
      .lookupFunction<Pointer<Void> Function(), Pointer<Void> Function()>(
        'CGSessionCopyCurrentDictionary',
      );
  late final _valueOf = _foundation
      .lookupFunction<
        Pointer<Void> Function(Pointer<Void>, Pointer<Void>),
        Pointer<Void> Function(Pointer<Void>, Pointer<Void>)
      >('CFDictionaryGetValue');
  late final _release = _foundation
      .lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('CFRelease');
  late final _true = _foundation.lookup<Pointer<Void>>('kCFBooleanTrue').value;

  /// The session's key that is true while its screen is locked, and away
  /// otherwise.
  late final _lockedKey = _string('CGSSessionScreenIsLocked');

  /// CGEventSourceStateID's kCGEventSourceStateCombinedSessionState: the
  /// input of everything this session hears.
  static const _thisSession = 0;

  /// Core Graphics' kCGAnyInputEventType.
  static const _anyInput = 0xFFFFFFFF;

  @override
  Future<void> refresh() async {}

  @override
  Duration get idle => Duration(
    milliseconds: (_secondsSince(_thisSession, _anyInput) * 1000).round(),
  );

  // With no session to read, as over SSH with nobody signed in, it counts
  // as unlocked, so a reading macOS can't give never holds back a call.
  @override
  bool get locked {
    final session = _copySession();
    if (session == nullptr) return false;
    try {
      return _valueOf(session, _lockedKey) == _true;
    } finally {
      _release(session);
    }
  }

  /// [text] as a CFString, which the app keeps.
  Pointer<Void> _string(String text) {
    final create = _foundation
        .lookupFunction<
          Pointer<Void> Function(Pointer<Void>, Pointer<Utf8>, Uint32),
          Pointer<Void> Function(Pointer<Void>, Pointer<Utf8>, int)
        >('CFStringCreateWithCString');
    const utf8 = 0x08000100;
    return using(
      (arena) => create(nullptr, text.toNativeUtf8(allocator: arena), utf8),
    );
  }
}
