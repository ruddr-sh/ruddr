import 'dart:async';
import 'dart:ffi';
import 'dart:io';

import 'libc.dart';
import 'wsl_distro.dart';

import '../process_tree.dart';
import '../starts/limits.dart';

/// Whether the app a server goes with is gone: the Mac app it came in (A539;
/// platform.md, *macOS*), whose bundle isn't where the server started from,
/// and is in the Trash or nowhere; or the app on Windows or Linux that put
/// the server in, by the name it gave it ([named]; A554; platform.md, *A
/// server goes with its app*).
///
/// An update that takes the app away for a moment never counts, nor does an
/// app you moved to another folder, which on a Mac [standsAt] finds by the
/// bundle itself, whatever it's named now, nor one that can't be told of. One
/// a login started from the Trash counts from its start.
final class AppGone {
  AppGone({
    required this.app,
    required this.exists,
    required this.standsAt,
    this.isSure,
    this.every = _tenSeconds,
    this.after = 6,
  });

  /// The bundle whose server [executable] is,
  /// `Contents/Resources/server/bundle/bin/main` in it, as the disk has it,
  /// held open from now on, so that it's found where it goes.
  factory AppGone.of(String executable) {
    var app = File(executable).parent;
    for (var up = 0; up < 5; up++) {
      app = app.parent;
    }
    final bundle = OpenFolder.at(app.path);
    return AppGone(
      app: app.path,
      exists: (path) => FileSystemEntity.typeSync(path) != _none,
      standsAt: () => bundle?.path,
    );
  }

  /// The app that put this server in, as install.sh kept its name in the
  /// server's unit ([variable]):
  ///
  /// - `windows:<family>`: its package's family on Windows, beside the WSL
  ///   this server runs in ([onWsl]). Windows keeps a folder by that name
  ///   for as long as it has the package, whatever its version or its
  ///   drive. Once that folder's gone, Windows is asked whether it has the
  ///   package ([isSure]), and must say that it doesn't.
  /// - `linux:<folder>`: the app's folder on this Linux, once its own
  ///   install.sh took it out, and said so in [dataFolder], the server's
  ///   ([takenOut]). A folder that isn't there says nothing by itself: you may
  ///   have moved it, or its drive may be away.
  ///
  /// None for a server put in by hand, which has no name, nor for a name
  /// that's neither.
  static AppGone? named(
    String? name, {
    required bool onWsl,
    required String dataFolder,
    Future<String?> Function() localAppData = WslDistro.localAppData,
    Future<bool?> Function(String family) hasPackage = WslDistro.hasPackage,
    Duration every = _tenSeconds,
  }) {
    if (name == null) return null;
    if (_family.firstMatch(name)?.group(1) case final family? when onWsl) {
      final folder = _PackageFolder(family, localAppData);
      return AppGone(
        app: family,
        exists: (_) => folder.mayBeThere(),
        standsAt: () => null,
        isSure: () async => await hasPackage(family) == false,
        every: every,
      );
    }
    if (_folder.firstMatch(name)?.group(1) case final folder?) {
      return AppGone(
        app: folder,
        exists: (folder) async =>
            await _textOf('$dataFolder/$takenOut') != '$name\n' ||
            await FileSystemEntity.type(folder) != _none,
        standsAt: () => null,
        every: every,
      );
    }
    return null;
  }

  /// The file, among the server's own, in which the `--remove` of Linux's
  /// app says which app it took out, by its name (`linux/install.sh`), until
  /// that app is put in again or the server's own uninstall.sh runs.
  static const takenOut = 'app.removed';

  /// What [file] holds; null where there's none to read.
  static Future<String?> _textOf(String file) async {
    try {
      return await File(file).readAsString();
    } on FileSystemException {
      return null;
    }
  }

  /// What names the app that put the server in, in install.sh's environment
  /// and then in the server's.
  static const variable = 'RUDDR_APP';

  /// A package's family: its name, and Windows' 13 characters for who
  /// publishes it.
  static final _family = RegExp(r'^windows:([A-Za-z0-9.-]+_[a-z0-9]{13})$');

  static final _folder = RegExp(r'^linux:(/.+)$', dotAll: true);

  static const _none = FileSystemEntityType.notFound;

  /// The app's folder, or its package's family.
  final String app;

  /// Whether the app is, or may be, at a path.
  final FutureOr<bool> Function(String path) exists;

  /// Where the bundle the server started from is now; null once it's
  /// deleted, and for an app known by its name.
  final String? Function() standsAt;

  /// Whether the app is gone, asked once, after the looks that found it so;
  /// null where they're enough. Another answer has the looks start again.
  final Future<bool> Function()? isSure;

  /// How often it looks.
  final Duration every;
  static const _tenSeconds = Duration(seconds: 10);

  /// How many looks in a row must find it gone: a minute's. Looks, not the
  /// clock, so that a computer that slept through the minute has it start
  /// again.
  final int after;

  Timer? _timer;
  var _looks = 0;
  var _looking = false;

  /// Calls [gone] once the app is, and watches no more until it's asked to
  /// again.
  void watch(void Function() gone) {
    _timer ??= Timer.periodic(every, (timer) async {
      if (_looking) return;
      _looking = true;
      try {
        _looks = await _isGone() ? _looks + 1 : 0;
        if (_looks < after) return;
        _looks = 0;
        if (await isSure?.call() == false) return;
      } on Object {
        // What can't be read never counts.
        _looks = 0;
        return;
      } finally {
        _looking = false;
      }
      if (!timer.isActive) return;
      timer.cancel();
      _timer = null;
      gone();
    });
  }

  void close() => _timer?.cancel();

  /// Whether the app is back since it was gone, or may be.
  Future<bool> isBack() async {
    try {
      return !await _isGone();
    } on Object {
      return true;
    }
  }

  Future<bool> _isGone() async {
    if (!inTrash(app) && await exists(app)) return false;
    final now = standsAt();
    return now == null || inTrash(now) || !await exists(now);
  }

  /// Whether [path] is in a Trash: yours, or another disk's.
  static bool inTrash(String path) =>
      path.split('/').any((part) => part == '.Trash' || part == '.Trashes');

  /// Whether something may be at [path]: something is, or the folder that
  /// would hold it can't be read, or names it all the same, as a link does
  /// whose drive is away.
  static Future<bool> mayBeAt(String path) async {
    if (await FileSystemEntity.type(path) != _none) return true;
    final cut = path.lastIndexOf('/');
    try {
      return await Directory(cut < 1 ? '/' : path.substring(0, cut))
          .list(followLinks: false)
          .any((entry) => entry.path.endsWith(path.substring(cut)));
    } on FileSystemException {
      return true;
    }
  }
}

/// The folder Windows keeps for the package [family], in its local app data,
/// which [localAppData] finds: asked at the first look, and again a minute
/// later while it can't be told.
final class _PackageFolder {
  _PackageFolder(this.family, this.localAppData);

  final String family;
  final Future<String?> Function() localAppData;

  /// How many looks pass between two asks.
  static const _looksBetween = 6;

  String? _local;
  var _asks = 0;

  Future<bool> mayBeThere() async {
    if (_local == null && _asks++ % _looksBetween == 0) {
      _local = await localAppData();
    }
    final local = _local;
    return local == null || await AppGone.mayBeAt('$local/Packages/$family');
  }
}

/// What a server does once the app it goes with is gone (A539, A554), in this
/// order: its agents end, each as Pause all pauses it; what Ruddr wrote in the
/// agents' own files comes out of them ([leaveAgents]; L709); its command goes;
/// the server stops, as a planned stop does; it forgets the boot it ran in
/// ([forgetBoot]); and the system lets go of its service ([letGo]), so that
/// nothing starts it for an app that isn't there. From its stop on it's gone
/// [leavesWithin], however busy it is ([endsInTime]; S983). Your data stays,
/// for the day Ruddr is put in again, and the pairing with it. hc, its core
/// and your agents' own commands stay too: they're yours to use without
/// Ruddr.
///
/// An app put in again while the agents end, which can take minutes, finds
/// its server there: where it [isBack] by then, the server stays, its agents
/// held as it left them, and this answers false.
///
/// The boot is forgotten so that its agents are still held on that day: a
/// server that starts in another boot than its last lifts a Pause all, as
/// after a restart of the computer (S700).
///
/// On a Mac, the login item itself stays in macOS's list: only the app can
/// take it out, and it registers it anew once it's back (ServerLoginItem).
Future<bool> leaveWithApp({
  required Future<void> Function() stopAgents,
  required Future<bool> Function() isBack,
  required Future<void> Function() leaveAgents,
  required String cli,
  required void Function(Duration within) endsInTime,
  required Future<void> Function() stop,
  required Future<void> Function() forgetBoot,
  required Future<void> Function() letGo,
  required void Function(String message) log,
}) async {
  Future<void> step(String what, Future<void> Function() does) async {
    try {
      await does();
    } on Object catch (error) {
      log('$what failed: $error');
    }
  }

  await step('ending the agents', stopAgents);
  if (await isBack()) {
    log('Ruddr is back, so its server stays, its agents held');
    return false;
  }
  await step("taking Ruddr's lines out of the agents' files", leaveAgents);
  await step('taking $cli away', () async {
    final file = File(cli);
    if (await file.exists()) await file.delete();
  });
  endsInTime(leavesWithin);
  await step('stopping', stop);
  await step('forgetting the boot', forgetBoot);
  await step('leaving its service', letGo);
  return true;
}

/// How long a server that leaves with its app has from its stop on: the stop's
/// own time ([EndsInTime.endsWithin]), then its system's to let go of its
/// service ([answersWithin]). Past it, the process ends as one its service
/// starts again, which finds its app gone still and leaves anew.
const leavesWithin = Duration(seconds: 40);

/// Has launchd let go of the server's job, [job], of [userId]'s own, which
/// ends the process it runs, this one.
Future<void> bootOut(String job, {required int userId}) async {
  final arguments = ['bootout', 'gui/$userId/$job'];
  final ran = await ranWithin(
    await Process.start('/bin/launchctl', arguments),
    answersWithin,
    executable: '/bin/launchctl',
    arguments: arguments,
  );
  if (ran.exitCode != 0) throw StateError('${ran.stderr}'.trim());
}

/// Has systemd run the uninstall.sh that install.sh left in [dataFolder],
/// which takes the service and the server's own files out and keeps your
/// data. It runs in a service of its own: it stops the server's, and with it
/// all that runs there. [environment] is the server's, whose
/// `XDG_DATA_HOME`, where its unit names one, finds the same folder.
///
/// The folder and that variable reach systemd beside the command, never in
/// it, where it would read a `$` or a `%` as its own.
///
/// systemd has [within] to answer.
Future<void> uninstallService(
  String dataFolder, {
  required Map<String, String> environment,
  Duration within = answersWithin,
}) async {
  final arguments = [
    '--user',
    '--collect',
    '--quiet',
    '--working-directory=$dataFolder',
    if (environment['XDG_DATA_HOME'] case final home?)
      '--setenv=XDG_DATA_HOME=$home',
    '/bin/sh',
    'uninstall.sh',
  ];
  final ran = await ranWithin(
    await Process.start('systemd-run', arguments, environment: environment),
    within,
    executable: 'systemd-run',
    arguments: arguments,
  );
  if (ran.exitCode != 0) throw StateError('${ran.stderr}'.trim());
}

/// A folder held open, which macOS then finds wherever it goes.
final class OpenFolder {
  OpenFolder._(this._descriptor);

  /// The folder at [path], held open; null where it can't be, and off a Mac,
  /// whose call this is.
  static OpenFolder? at(String path) {
    if (!Platform.isMacOS) return null;
    final name = cString(path);
    try {
      final descriptor = _open(name, _readOnly | _closeOnExec);
      return descriptor < 0 ? null : OpenFolder._(descriptor);
    } finally {
      freeC(name);
    }
  }

  final int _descriptor;

  /// Where it is now (`fcntl`'s F_GETPATH); null once it's deleted.
  String? get path {
    final room = cString(' ' * _longest);
    try {
      return _fcntl(_descriptor, _getPath, room) < 0 ? null : cText(room);
    } finally {
      freeC(room);
    }
  }

  // macOS's fcntl.h and syslimits.h.
  static const _readOnly = 0x0;
  static const _closeOnExec = 0x1000000;
  static const _getPath = 50;
  static const _longest = 1024;

  static final _system = DynamicLibrary.process();

  static final _open = _system
      .lookupFunction<
        Int32 Function(Pointer<Uint8>, Int32),
        int Function(Pointer<Uint8>, int)
      >('open');

  // Its third argument goes as a variable one's does, which Apple's own
  // processors pass apart from the others.
  static final _fcntl = _system
      .lookupFunction<
        Int32 Function(Int32, Int32, VarArgs<(Pointer<Uint8>,)>),
        int Function(int, int, Pointer<Uint8>)
      >('fcntl');
}
