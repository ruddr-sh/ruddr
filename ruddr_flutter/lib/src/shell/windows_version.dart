import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// When this PC's Windows started, by its own clock now and how long it says
/// it has run, asleep or not; null off Windows. A shutdown that Windows starts
/// quickly from isn't a start of it, nor does it finish what waits for one.
DateTime? windowsStarted() {
  if (!Platform.isWindows) return null;
  final ran = DynamicLibrary.open(
    'kernel32.dll',
  ).lookupFunction<Uint64 Function(), int Function()>('GetTickCount64');
  return DateTime.now().subtract(Duration(milliseconds: ran()));
}

/// Which Windows a PC runs: its [build], as 19045 is the last Windows 10's,
/// and the [update] of that build it's at, which Windows shows beside it, as
/// in 19045.2311.
final class WindowsVersion {
  const WindowsVersion(this.build, this.update);

  final int build;
  final int update;

  /// Whether its own `wsl.exe` puts today's WSL in. On Windows 10 and the
  /// first Windows 11 an update of November 2022 taught it to, KB5020030 and
  /// KB5019157; every later build came with it (A508).
  bool get putsWslIn => switch (build) {
    >= 19041 && <= 19045 => update >= 2311,
    22000 => update >= 1281,
    _ => true,
  };

  /// This PC's, as its registry has it; null where that doesn't say, and off
  /// Windows.
  static WindowsVersion? here() => Platform.isWindows ? _asked() : null;

  static const _key = r'SOFTWARE\Microsoft\Windows NT\CurrentVersion';

  /// HKEY_LOCAL_MACHINE: 0x80000002 as a LONG, widened to a pointer, so
  /// negative.
  static const _localMachine = 0x80000002 - 0x100000000;

  /// `RegGetValueW` gives a string alone, or a number of 32 bits alone.
  static const _string = 0x02;
  static const _number = 0x10;

  static WindowsVersion? _asked() => using((arena) {
    final get = DynamicLibrary.open('advapi32.dll')
        .lookupFunction<
          Int32 Function(
            IntPtr,
            Pointer<Utf16>,
            Pointer<Utf16>,
            Uint32,
            Pointer<Uint32>,
            Pointer<Void>,
            Pointer<Uint32>,
          ),
          int Function(
            int,
            Pointer<Utf16>,
            Pointer<Utf16>,
            int,
            Pointer<Uint32>,
            Pointer<Void>,
            Pointer<Uint32>,
          )
        >('RegGetValueW');
    const room = 64;
    final value = arena<Uint8>(room);
    final size = arena<Uint32>();
    bool has(String name, int kind) {
      size.value = room;
      return get(
            _localMachine,
            _key.toNativeUtf16(allocator: arena),
            name.toNativeUtf16(allocator: arena),
            kind,
            nullptr,
            value.cast(),
            size,
          ) ==
          0;
    }

    if (!has('CurrentBuildNumber', _string)) return null;
    final build = int.tryParse(value.cast<Utf16>().toDartString());
    if (build == null || !has('UBR', _number)) return null;
    return WindowsVersion(build, value.cast<Uint32>().value);
  });
}
