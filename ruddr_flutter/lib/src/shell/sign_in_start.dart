import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'windows_package.dart';

// The app's entry in Windows' Startup apps (platform.md, *The app sets up
// its own server*; run-anywhere/p1 A): a value of the Run key, which runs
// the app with [SignInStart.flag] when you sign in. That run opens no window
// and starts no engine: the runner waits 3 minutes, then starts WSL and
// holds it for 10, as Start the WSL does, which starts nothing in a distro
// that runs already, and ends (`windows/runner/sign_in_start.cpp`).
//
// An app that runs from a package writes no entry ([SignInStart.forStart]):
// its package's startup task runs it with the same flag
// (`windows/package/AppxManifest.xml`), and the runner reads the distro
// from the file the app keeps it in (`wsl.dart`'s WslFile).

/// The registry as the app writes and reads it: a key's string values under
/// HKEY_CURRENT_USER, and whether a key is there. Windows' is
/// [WindowsRegistry]; a test keeps one of its own.
abstract interface class Registry {
  /// Sets [name] in [key], made when missing, to the string [value].
  void write(String key, String name, String value);

  /// Whether [key] is there, under HKEY_CURRENT_USER, or, when
  /// [ofMachine], under HKEY_LOCAL_MACHINE.
  bool has(String key, {bool ofMachine = false});
}

/// Why the registry refused a write: its status, as Windows gives it.
final class RegistryFailed implements Exception {
  const RegistryFailed(this.status);

  final int status;

  @override
  String toString() => 'the registry refused it, with status $status';
}

/// The app's entry in Startup apps: [name] in [root]'s `Run` key, which
/// runs [executable] with [flag] and the distro to start. Its switch there,
/// which Windows keeps under the same name in `Explorer\StartupApproved\Run`,
/// stays yours: the app never writes it, and keeps the entry's name.
final class SignInStart {
  const SignInStart({
    required this.registry,
    required this.executable,
    this.root = currentVersion,
  });

  /// The entry this start of the app writes in [registry], for
  /// [executable]: an installed build's, which [build] names. A build of
  /// your own, as a probe's, writes none, nor does one that runs from a
  /// [package], whose startup task is its start at sign-in.
  static SignInStart? forStart({
    required String build,
    required WindowsPackage? package,
    required Registry registry,
    required String executable,
  }) => build.isEmpty || package != null
      ? null
      : SignInStart(registry: registry, executable: executable);

  /// Where Windows keeps the Run key, under HKEY_CURRENT_USER.
  static const currentVersion = r'Software\Microsoft\Windows\CurrentVersion';

  /// The entry's name, which Startup apps lists by the executable's own.
  static const name = 'Ruddr';

  /// The flag the runner takes as the entry's run.
  static const flag = '--sign-in-start';

  final Registry registry;

  /// The app's executable, as it runs now: an update's new path included.
  final String executable;

  /// The key the Run key is in: [currentVersion], else a test's own.
  final String root;

  /// The entry that starts [distro], else WSL's default.
  String entryFor(String? distro) => [
    '"$executable"',
    flag,
    if (distro != null) ...['--distro', distro],
  ].join(' ');

  /// Writes the entry that starts [distro], else WSL's default, as the app
  /// starts and as its server names another. One the registry refuses is
  /// left as it was, and the app goes on.
  void keep(String? distro) {
    try {
      registry.write('$root\\Run', name, entryFor(distro));
    } on RegistryFailed {
      // The entry stays as it was.
    }
  }
}

/// Opening the app again by itself at your next sign-in, once, after a
/// restart it asked for (startup.md, *The first minutes*; A465): by
/// Windows' own `RunOnce`, which Windows empties as it runs it.
///
/// What a package writes in the registry is private to it, so Windows would
/// never see it there. In one, the app leaves a [mark] instead, a file its
/// package's startup task finds as you sign in, which then opens the window
/// at once (`windows/runner/sign_in_start.cpp`).
final class OpensAgain {
  const OpensAgain({
    required this.registry,
    required this.executable,
    this.mark,
  });

  final Registry registry;

  /// The app's executable, as it runs now.
  final String executable;

  /// The file a package's startup task finds; none for an app with no
  /// package.
  final File? mark;

  /// Where Windows keeps what it runs once.
  static const key = '${SignInStart.currentVersion}\\RunOnce';

  /// The file's name, beside the app's others.
  static const markName = 'open-again';

  /// Asks for it. One Windows refuses leaves you to open the app yourself,
  /// which goes on from where it was all the same.
  Future<void> ask() async {
    try {
      if (mark case final mark?) {
        await mark.create(recursive: true);
      } else {
        registry.write(key, SignInStart.name, '"$executable"');
      }
    } on RegistryFailed {
      // Not asked.
    } on FileSystemException {
      // Not asked.
    }
  }

  /// The app opened: a mark its startup task hasn't found, as where you
  /// opened the app yourself first, opens nothing later.
  Future<void> opened() async {
    try {
      await mark?.delete();
    } on FileSystemException {
      // None left.
    }
  }
}

/// The app's entry in Startup apps, which `main` sets on an installed
/// Windows build whose server runs in WSL; none elsewhere, or in a package.
final signInStartProvider = Provider<SignInStart?>((ref) => null);

/// Windows' registry, written through dart:ffi, as the PC's presence is
/// read (`pc_presence.dart`).
final class WindowsRegistry implements Registry {
  WindowsRegistry();

  final _advapi32 = DynamicLibrary.open('advapi32.dll');

  late final _create = _advapi32
      .lookupFunction<
        Int32 Function(
          IntPtr,
          Pointer<Utf16>,
          Uint32,
          Pointer<Utf16>,
          Uint32,
          Uint32,
          Pointer<Void>,
          Pointer<IntPtr>,
          Pointer<Uint32>,
        ),
        int Function(
          int,
          Pointer<Utf16>,
          int,
          Pointer<Utf16>,
          int,
          int,
          Pointer<Void>,
          Pointer<IntPtr>,
          Pointer<Uint32>,
        )
      >('RegCreateKeyExW');
  late final _set = _advapi32
      .lookupFunction<
        Int32 Function(
          IntPtr,
          Pointer<Utf16>,
          Uint32,
          Uint32,
          Pointer<Uint8>,
          Uint32,
        ),
        int Function(int, Pointer<Utf16>, int, int, Pointer<Uint8>, int)
      >('RegSetValueExW');
  late final _open = _advapi32
      .lookupFunction<
        Int32 Function(IntPtr, Pointer<Utf16>, Uint32, Uint32, Pointer<IntPtr>),
        int Function(int, Pointer<Utf16>, int, int, Pointer<IntPtr>)
      >('RegOpenKeyExW');
  late final _close = _advapi32
      .lookupFunction<Int32 Function(IntPtr), int Function(int)>('RegCloseKey');

  /// HKEY_CURRENT_USER: 0x80000001 as a LONG, widened to a pointer, so
  /// negative.
  static const _currentUser = 0x80000001 - 0x100000000;

  /// HKEY_LOCAL_MACHINE, as [_currentUser].
  static const _localMachine = 0x80000002 - 0x100000000;

  static const _keyQueryValue = 0x0001;
  static const _keySetValue = 0x0002;
  static const _regSz = 1;

  @override
  void write(String key, String name, String value) => using((arena) {
    final opened = arena<IntPtr>();
    final created = _create(
      _currentUser,
      key.toNativeUtf16(allocator: arena),
      0,
      nullptr,
      0,
      _keySetValue,
      nullptr,
      opened,
      nullptr,
    );
    if (created != 0) throw RegistryFailed(created);
    try {
      final data = value.toNativeUtf16(allocator: arena);
      final set = _set(
        opened.value,
        name.toNativeUtf16(allocator: arena),
        0,
        _regSz,
        data.cast(),
        (value.length + 1) * sizeOf<Uint16>(),
      );
      if (set != 0) throw RegistryFailed(set);
    } finally {
      _close(opened.value);
    }
  });

  @override
  bool has(String key, {bool ofMachine = false}) => using((arena) {
    final opened = arena<IntPtr>();
    final found = _open(
      ofMachine ? _localMachine : _currentUser,
      key.toNativeUtf16(allocator: arena),
      0,
      _keyQueryValue,
      opened,
    );
    if (found != 0) return false;
    _close(opened.value);
    return true;
  });
}
