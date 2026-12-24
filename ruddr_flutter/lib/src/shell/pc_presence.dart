import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether you're at the PC, as the calls' place reads it (calls.md, *A42's
/// answers*): how long since its last input, and whether its screen is
/// locked, as each desktop tells them.
abstract interface class PcPresence {
  /// How long since the PC's last input, keyboard or mouse; null where the
  /// desktop doesn't tell, which counts you there.
  Duration? get idle;

  /// Whether this session's screen is locked.
  bool get locked;

  /// Asks the desktop for both again, where it answers only in its own
  /// time, as Linux's do over D-Bus. Windows and a Mac tell them as they're
  /// read.
  Future<void> refresh();
}

/// The PC's presence, which `main` sets on a desktop; with none, the app
/// counts you there whenever its window has the focus.
final pcPresenceProvider = Provider<PcPresence?>((ref) => null);

/// Windows' own presence, read through dart:ffi as A42's probe did
/// (`docs/probes/a42-probe.txt`): GetLastInputInfo's last input, and
/// WTSQuerySessionInformation's session flags for the lock.
final class WindowsPresence implements PcPresence {
  WindowsPresence();

  final _user32 = DynamicLibrary.open('user32.dll');
  final _kernel32 = DynamicLibrary.open('kernel32.dll');
  final _wtsapi32 = DynamicLibrary.open('wtsapi32.dll');

  late final _getLastInputInfo = _user32
      .lookupFunction<
        Int32 Function(Pointer<_LastInputInfo>),
        int Function(Pointer<_LastInputInfo>)
      >('GetLastInputInfo');
  late final _getTickCount = _kernel32
      .lookupFunction<Uint32 Function(), int Function()>('GetTickCount');
  late final _processIdToSessionId = _kernel32
      .lookupFunction<
        Int32 Function(Uint32, Pointer<Uint32>),
        int Function(int, Pointer<Uint32>)
      >('ProcessIdToSessionId');
  late final _query = _wtsapi32
      .lookupFunction<
        Int32 Function(
          IntPtr,
          Uint32,
          Int32,
          Pointer<Pointer<Uint8>>,
          Pointer<Uint32>,
        ),
        int Function(int, int, int, Pointer<Pointer<Uint8>>, Pointer<Uint32>)
      >('WTSQuerySessionInformationW');
  late final _free = _wtsapi32
      .lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('WTSFreeMemory');

  /// WTS_INFO_CLASS's WTSSessionInfoEx.
  static const _sessionInfoEx = 25;

  /// Where WTSINFOEXW keeps its level-1 SessionFlags: after its 4-byte
  /// level, its union starts 8-aligned, at SessionId, SessionState, then
  /// the flags.
  static const _flagsAt = 16;

  @override
  Future<void> refresh() async {}

  @override
  Duration? get idle {
    final info = calloc<_LastInputInfo>()
      ..ref.cbSize = sizeOf<_LastInputInfo>();
    try {
      if (_getLastInputInfo(info) == 0) return null;
      // Both are milliseconds since Windows started, wrapping at 2^32.
      final idle = (_getTickCount() - info.ref.dwTime) & 0xFFFFFFFF;
      return Duration(milliseconds: idle);
    } finally {
      calloc.free(info);
    }
  }

  // SessionFlags: 0 is locked and 1 unlocked from Windows 8 on; anything
  // else, or a failed read, counts as unlocked, so a reading Windows can't
  // give never holds back a toast.
  @override
  bool get locked {
    final session = calloc<Uint32>();
    final buffer = calloc<Pointer<Uint8>>();
    final bytes = calloc<Uint32>();
    try {
      if (_processIdToSessionId(pid, session) == 0) return false;
      if (_query(0, session.value, _sessionInfoEx, buffer, bytes) == 0) {
        return false;
      }
      final flags = (buffer.value + _flagsAt).cast<Int32>().value;
      _free(buffer.value.cast());
      return flags == 0;
    } finally {
      calloc
        ..free(session)
        ..free(buffer)
        ..free(bytes);
    }
  }
}

/// Windows' LASTINPUTINFO.
final class _LastInputInfo extends Struct {
  @Uint32()
  external int cbSize;

  @Uint32()
  external int dwTime;
}
