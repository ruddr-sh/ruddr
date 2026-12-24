import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// The processor a Windows PC has, by the number Windows gives its kind
/// (`IMAGE_FILE_MACHINE_*`), which says whether Ruddr's server runs there
/// (startup.md, *The first minutes*; A495).
///
/// It's the PC's own that is asked for, by `IsWow64Process2`. The app is a
/// program for Intel's and AMD's processors, which an ARM PC runs too, and
/// what Windows says of the program there, `PROCESSOR_ARCHITECTURE` as well,
/// is what the program was made for.
abstract final class WindowsProcessor {
  /// Intel's and AMD's of 64 bits, the ones Ruddr's server is made for.
  static const x64 = 0x8664;

  /// ARM's of 64 bits, as Snapdragon's.
  static const arm64 = 0xAA64;

  /// This PC's; null where Windows doesn't say, and off Windows.
  static int? here() => Platform.isWindows ? _asked() : null;

  static int? _asked() => using((arena) {
    final kernel = DynamicLibrary.open('kernel32.dll');
    const name = 'IsWow64Process2';
    if (!kernel.providesSymbol(name)) return null;
    final process = kernel.lookupFunction<IntPtr Function(), int Function()>(
      'GetCurrentProcess',
    );
    final ask = kernel
        .lookupFunction<
          Int32 Function(IntPtr, Pointer<Uint16>, Pointer<Uint16>),
          int Function(int, Pointer<Uint16>, Pointer<Uint16>)
        >(name);
    final program = arena<Uint16>();
    final machine = arena<Uint16>();
    return ask(process(), program, machine) == 0 ? null : machine.value;
  });
}
