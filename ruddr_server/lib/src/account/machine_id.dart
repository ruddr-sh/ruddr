import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import '../machine/this_machine.dart' show MachineOs;
import '../machine/wsl_distro.dart';
import '../process_tree.dart';
import '../starts/limits.dart';
import '../starts/starts.dart';

/// This machine's id for Ruddr's cloud (S418; payments.md, Signing in and
/// the plan): the SHA-256 of a fixed Ruddr salt and the system's own id
/// for the machine, in hex, so it holds across Ruddr's reinstalls, a fresh
/// data folder's included, and the system's id never leaves the machine.
///
/// The system's id is macOS's `IOPlatformUUID`; inside Windows, Windows'
/// `MachineGuid`, read with its `reg.exe` through WSL's interop, so a new
/// WSL distro is the same machine; else Linux's `/etc/machine-id`, or
/// D-Bus's copy of it. A WSL whose interop is off reads its own
/// `/etc/machine-id`, and says so in the server's log once.
final class MachineId {
  MachineId({
    required this.os,
    this.vm,
    this.root = '',
    this.ioreg = '/usr/sbin/ioreg',
    this.within = windowsAnswersWithin,
    String wslpath = 'wslpath',
    Future<String?> Function()? windowsDrive,
    void Function(String message)? log,
  }) : _windowsDrive =
           windowsDrive ??
           (() => WslDistro.driveInTime(wslpath: wslpath, within: within)),
       _log = log ?? ((_) {});

  /// The system the server runs on.
  final MachineOs os;

  /// The VM it runs in, as ThisMachine.vm names it: `WSL` inside Windows.
  final String? vm;

  /// Where the system's own files are, `/etc/machine-id` among them: the
  /// root, unless a test names a scratch one.
  final String root;

  /// macOS's `ioreg`, which tells `IOPlatformUUID`.
  final String ioreg;

  /// How long each of the system's own programs may take, of those that tell
  /// its id.
  final Duration within;

  /// Windows' drive C: as WSL mounts it, `/mnt/c`, as its `wslpath` tells it
  /// ([WslDistro.driveInTime]), whose `Windows/System32/reg.exe` reads
  /// `MachineGuid`.
  final Future<String?> Function() _windowsDrive;

  final void Function(String message) _log;

  /// The salt the system's id is hashed with: Ruddr's, the same on every
  /// machine, so another program hashing the same id gets another.
  static const salt = 'ruddr.sh machine id, 2026-12';

  /// Where Windows keeps `MachineGuid`.
  static const _cryptography = r'HKLM\SOFTWARE\Microsoft\Cryptography';

  Future<String?>? _read;

  /// The machine's id: read once, then given again. Null when the system's
  /// id couldn't be read, which is logged; and asked again the next time when
  /// its program only took too long, as it may yet say it, and another id in
  /// its place would be another machine to the cloud (S902).
  Future<String?> read() => _read ??= _idNow();

  Future<String?> _idNow() async {
    final String? system;
    try {
      system = await _systemId();
    } on TookTooLong catch (error) {
      _read = null;
      _log(
        'this machine\'s id couldn\'t be read now, so it can\'t sign in: '
        '${error.executable}: ${error.message}',
      );
      return null;
    }
    if (system == null) {
      _log('this machine\'s id couldn\'t be read, so it can\'t sign in');
      return null;
    }
    return hashOf(system);
  }

  /// The id Ruddr's cloud knows the machine by whose system's id is
  /// [system], its case and the spaces around it aside.
  static String hashOf(String system) => sha256
      .convert(utf8.encode('$salt\n${system.trim().toLowerCase()}'))
      .toString();

  Future<String?> _systemId() async {
    if (os == MachineOs.macOS) return _platformUuid();
    if (vm == 'WSL') {
      final (guid, why) = await _machineGuid();
      if (guid != null) return guid;
      _log(
        'Windows\' MachineGuid couldn\'t be read ($why): this machine\'s id '
        'is WSL\'s own /etc/machine-id, which a new distro changes',
      );
    }
    return _linuxId();
  }

  /// `IOPlatformUUID`, as `ioreg -rd1 -c IOPlatformExpertDevice` tells it.
  Future<String?> _platformUuid() async {
    try {
      final told = await Starts.here.run(ioreg, [
        '-rd1',
        '-c',
        'IOPlatformExpertDevice',
      ], within: within);
      if (told.exitCode != 0) return null;
      return RegExp(
        r'"IOPlatformUUID"\s*=\s*"([^"]+)"',
      ).firstMatch('${told.stdout}')?[1];
    } on TookTooLong {
      rethrow;
    } on ProcessException {
      return null;
    }
  }

  /// Windows' `MachineGuid`, as `reg.exe query` prints it, or why not.
  Future<(String?, String)> _machineGuid() async {
    final drive = await _windowsDrive();
    if (drive == null) return (null, 'Windows\' drive C: isn\'t mounted');
    try {
      final told = await Starts.here.run(
        '$drive/Windows/System32/reg.exe',
        ['query', _cryptography, '/v', 'MachineGuid'],
        // Windows' own folder: a WSL one is a UNC path Windows warns of.
        workingDirectory: drive,
        within: within,
      );
      if (told.exitCode != 0) {
        return (null, 'reg.exe ended with ${told.exitCode}');
      }
      final guid = RegExp(
        r'^\s*MachineGuid\s+REG_SZ\s+(\S+)\s*$',
        multiLine: true,
      ).firstMatch('${told.stdout}')?[1];
      return (guid, 'reg.exe printed none');
    } on TookTooLong {
      rethrow;
    } on ProcessException catch (error) {
      return (null, error.message);
    }
  }

  /// Linux's `/etc/machine-id`, else D-Bus's `/var/lib/dbus/machine-id`.
  String? _linuxId() {
    for (final path in ['/etc/machine-id', '/var/lib/dbus/machine-id']) {
      try {
        final id = File('$root$path').readAsStringSync().trim();
        if (id.isNotEmpty) return id;
      } on FileSystemException {
        // The next one.
      }
    }
    return null;
  }
}
