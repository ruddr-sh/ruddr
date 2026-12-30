import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

/// The C library's own calls the server makes where dart:io has none,
/// looked up in this process, as [outputTo] (server_log.dart) and the
/// memory log's glibc calls are: Linux's glibc, macOS's libSystem.
final _system = DynamicLibrary.process();

final _malloc = _system
    .lookupFunction<
      Pointer<Uint8> Function(IntPtr),
      Pointer<Uint8> Function(int)
    >('malloc');

final _free = _system
    .lookupFunction<
      Void Function(Pointer<Uint8>),
      void Function(Pointer<Uint8>)
    >('free');

// mode_t is 32 bits on Linux and 16 on macOS; a mode, under 0o10000,
// passes alike in either's register.
final _chmod = _system
    .lookupFunction<
      Int32 Function(Pointer<Uint8>, Uint32),
      int Function(Pointer<Uint8>, int)
    >('chmod');

final _link = _system
    .lookupFunction<
      Int32 Function(Pointer<Uint8>, Pointer<Uint8>),
      int Function(Pointer<Uint8>, Pointer<Uint8>)
    >('link');

final _strerror = _system
    .lookupFunction<
      Pointer<Uint8> Function(Int32),
      Pointer<Uint8> Function(int)
    >('strerror');

/// Where the calling thread's `errno` is: glibc's `__errno_location`,
/// macOS's `__error`.
final _errno = _system
    .lookupFunction<Pointer<Int32> Function(), Pointer<Int32> Function()>(
      Platform.isMacOS ? '__error' : '__errno_location',
    );

final _exitNow = _system
    .lookupFunction<Void Function(Int32), void Function(int)>('_exit');

/// Ends this process with [code] at once, whatever its threads do (S983;
/// _exit(2)). Dart's own [exit] first writes out what C holds of the log, so
/// where nobody reads that log, and a write to it stands, it never ends.
Never exitNow(int code) {
  if (!Platform.isWindows) _exitNow(code);
  exit(code);
}

// macOS's alone; a `clockid_t` is an enum, 32 bits.
final _clockNanoseconds = _system
    .lookupFunction<Uint64 Function(Int32), int Function(int)>(
      'clock_gettime_nsec_np',
    );

/// How long this Mac has been awake since it booted, by the clock of its own
/// that stands still while it sleeps, `CLOCK_UPTIME_RAW` (clock_gettime(3)):
/// Dart's own, a [Stopwatch]'s and its timers', runs on there.
Duration macAwake() =>
    Duration(microseconds: _clockNanoseconds(_clockUptimeRaw) ~/ 1000);

/// `CLOCK_UPTIME_RAW`, in macOS's `<time.h>`.
const _clockUptimeRaw = 8;

/// Whether this Mac runs on its battery, or on what a power cut left it, as
/// IOKit's `IOPSGetTimeRemainingEstimate` tells: `kIOPSTimeRemainingUnlimited`,
/// -2, on its adapter, and for a Mac with no battery.
bool macOnBattery() => _timeRemaining() != _unlimited;

final _timeRemaining =
    DynamicLibrary.open(
      '/System/Library/Frameworks/IOKit.framework/IOKit',
    ).lookupFunction<Double Function(), double Function()>(
      'IOPSGetTimeRemainingEstimate',
    );
const _unlimited = -2.0;

/// [text] as C's, its UTF-8 bytes then a 0, in memory of its own, which
/// [freeC] gives back.
Pointer<Uint8> cString(String text) {
  final bytes = utf8.encode(text);
  final pointer = _malloc(bytes.length + 1);
  pointer.asTypedList(bytes.length + 1)
    ..setAll(0, bytes)
    ..[bytes.length] = 0;
  return pointer;
}

/// Gives back [pointer]'s memory, a [cString]'s.
void freeC(Pointer<Uint8> pointer) => _free(pointer);

/// Sets [path]'s mode to [mode], as `chmod` does (chmod(2)).
///
/// Throws [FileSystemException] naming [path], with `errno`'s [OSError],
/// when it fails.
void chmod(String path, int mode) {
  final name = cString(path);
  try {
    if (_chmod(name, mode) == 0) return;
    throw _failed('chmod ${mode.toRadixString(8)}', path);
  } finally {
    freeC(name);
  }
}

/// Gives the file at [path] the name [name] too.
typedef LinkFile = void Function(String path, String name);

/// Gives the file at [path] the name [name] too, on the same disk, as `ln`
/// does (link(2)): one file, its bytes once, under either name, until the
/// last of them goes.
///
/// Throws [FileSystemException] naming [name], with `errno`'s [OSError],
/// when it fails, as on a disk that takes no links.
void hardLink(String path, String name) {
  final from = cString(path);
  final to = cString(name);
  try {
    if (_link(from, to) == 0) return;
    throw _failed('link', name);
  } finally {
    freeC(from);
    freeC(to);
  }
}

/// The failure of [call] on [path] that `errno` tells, read at once.
FileSystemException _failed(String call, String path) {
  final code = _errno().value;
  return FileSystemException(
    call,
    path,
    OSError(cText(_strerror(code)), code),
  );
}

/// The C string at [pointer], read up to its 0.
String cText(Pointer<Uint8> pointer) {
  var length = 0;
  while (pointer[length] != 0) {
    length++;
  }
  return utf8.decode(pointer.asTypedList(length), allowMalformed: true);
}
