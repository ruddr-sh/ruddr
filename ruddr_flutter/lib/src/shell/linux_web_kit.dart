import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview_platform_interface/flutter_inappwebview_platform_interface.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// The WebKit the app carries on Linux, which draws its pages and sites there
// (A485; platform.md, *How people get it*). WebKit keeps each page in a
// sandbox, and where a system refuses it one, it ends the whole app: so the
// app tries a sandbox of its own first, and starts WebKit only once one holds.
// Without it, a page opens in your browser, and its place says why.

/// Why the app draws no pages on this Linux ([LinuxWebKit]).
@immutable
sealed class PagesRefused {
  const PagesRefused();

  /// What a page's place says of it; null for nothing to say.
  String? get words;

  /// What you run once in a terminal to have them draw, by its words' end;
  /// null for none.
  String? get command;
}

/// The system refuses a program a sandbox until it's told to allow it, as
/// Ubuntu does from 24.04 on: [system], by its own name, and the [command]
/// that allows it.
final class PagesNotAllowed extends PagesRefused {
  const PagesNotAllowed({required this.system, required this.command});

  final String system;

  @override
  final String command;

  @override
  String get words =>
      "$system doesn't let Ruddr draw pages yet. Run this once in a terminal:";

  @override
  bool operator ==(Object other) =>
      other is PagesNotAllowed &&
      other.system == system &&
      other.command == command;

  @override
  int get hashCode => Object.hash(system, command);
}

/// The programs the sandbox is made with aren't there: [names], the packages
/// that bring them, and the [command] that adds them, where the app knows this
/// Linux's.
final class PagesLack extends PagesRefused {
  const PagesLack(this.names, {this.command});

  final List<String> names;

  @override
  final String? command;

  @override
  String get words {
    final lacks =
        'This Linux lacks ${names.join(' and ')}, which Ruddr draws pages with.';
    if (command == null) return lacks;
    return '$lacks Add ${names.length == 1 ? 'it' : 'them'} with:';
  }

  @override
  bool operator ==(Object other) =>
      other is PagesLack &&
      listEquals(other.names, names) &&
      other.command == command;

  @override
  int get hashCode => Object.hash(Object.hashAll(names), command);
}

/// This Linux refuses the sandbox, or WebKit itself, for a reason the app
/// knows no way around.
final class PagesNotHere extends PagesRefused {
  const PagesNotHere();

  @override
  String get words => "This Linux doesn't let Ruddr draw pages.";

  @override
  String? get command => null;
}

/// This build carries no WebKit, as one of your own (linux/webkit/stage.sh).
final class PagesNotCarried extends PagesRefused {
  const PagesNotCarried();

  @override
  String? get words => null;

  @override
  String? get command => null;
}

/// The WebKit beside the app's program on Linux: whether a page's sandbox
/// holds here, tried through the program WebKit starts it with
/// ([_sandbox]), and, once it does, WebKit started and the environment every
/// view takes, whose sign-ins stay in the folder [keeps].
class LinuxWebKit {
  /// The one beside the program at [executable], reading the system's own
  /// files under [root]; [home], your home folder, is written `~` in the
  /// command it gives.
  LinuxWebKit({
    required String executable,
    required this.keeps,
    this.home,
    this.root = '',
  }) : _app = File(executable).parent.path {
    // By its own name from the start, since the link goes on to name the next
    // version's (linux/install.sh). A link to none, as an update cut short
    // leaves it, carries none.
    final carried = Directory('$_app/webkit');
    _folder = carried.existsSync() ? carried.resolveSymbolicLinksSync() : null;
  }

  /// Where its pages' sign-ins and what they keep stay.
  final String keeps;
  final String? home;
  final String root;
  final String _app;
  late final String? _folder;

  /// Loads WebKit, and the plugin that draws with it
  /// (third_party/flutter_inappwebview_linux, carried_web_kit.cc).
  static const channel = MethodChannel('ruddr/web_kit');

  /// How long a try of the sandbox may take, past which it's refused.
  static const _longest = Duration(seconds: 10);

  /// Why it draws no pages here, as it last tried; null while it draws them,
  /// or before it first tried.
  ValueListenable<PagesRefused?> get refused => _refused;
  final _refused = ValueNotifier<PagesRefused?>(null);

  final _environment = Completer<PlatformWebViewEnvironment?>();

  /// What each view is made in: it comes once WebKit has started, so that no
  /// view is made while it's refused, and each waits in its place meanwhile.
  Future<PlatformWebViewEnvironment?> get environment => _environment.future;

  Future<PagesRefused?>? _trying;

  /// Why it draws no pages here, tried now, unless a try is on its way or it
  /// has started; null once it draws them. Tried again, as once you ran what
  /// it asked for, it starts where it's allowed since.
  Future<PagesRefused?> tried() async {
    if (_environment.isCompleted) return null;
    return _refused.value = await (_trying ??= _start().whenComplete(
      () => _trying = null,
    ));
  }

  /// Why it draws no pages here, as it last tried, or as it first tries.
  Future<PagesRefused?> get answer async => _refused.value ?? await tried();

  Future<PagesRefused?> _start() async {
    final folder = _folder;
    if (folder == null) return const PagesNotCarried();
    final refused = await _sandboxed(folder);
    if (refused != null) return refused;
    try {
      await channel.invokeMethod<void>('load', folder);
      final environment = await PlatformWebViewEnvironment.static().create(
        settings: WebViewEnvironmentSettings(userDataFolder: keeps),
      );
      _environment.complete(environment);
      return null;
    } on PlatformException catch (error, stack) {
      // As where a library it needs is missing: the app runs on without it.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription('while starting WebKit'),
        ),
      );
      return const PagesNotHere();
    }
  }

  /// Why a sandbox like a page's doesn't hold here; null when it does.
  Future<PagesRefused?> _sandboxed(String folder) async {
    const proxy = '/usr/bin/xdg-dbus-proxy';
    final lacks = [
      if (!File('$root/usr/bin/bwrap').existsSync()) 'bubblewrap',
      if (!File('$root$proxy').existsSync()) 'xdg-dbus-proxy',
    ];
    if (lacks.isNotEmpty) return PagesLack(lacks, command: _adds(lacks));
    // As WebKit makes a page's: the system's files to read, and nothing else
    // of it shared.
    final held = await _runs('$folder/bwrap', [
      ...['--ro-bind', '/', '/', '--proc', '/proc', '--dev', '/dev'],
      ...['--unshare-all', proxy, '--version'],
    ]);
    if (held) return null;
    final allows = File('$_app/allow-pages.sh');
    if (_read('/proc/sys/kernel/apparmor_restrict_unprivileged_userns') ==
            '1' &&
        allows.existsSync()) {
      return PagesNotAllowed(
        system: _system,
        command: 'sudo sh ${_word(allows.path)}',
      );
    }
    return const PagesNotHere();
  }

  /// Whether [program] runs with [arguments], and ends well in time.
  static Future<bool> _runs(String program, List<String> arguments) async {
    try {
      final running = await Process.start(program, arguments);
      unawaited(running.stdout.drain<void>());
      unawaited(running.stderr.drain<void>());
      final code = await running.exitCode.timeout(
        _longest,
        onTimeout: () {
          running.kill(ProcessSignal.sigkill);
          return -1;
        },
      );
      return code == 0;
    } on ProcessException {
      return false;
    }
  }

  /// What adds [packages] here, named alike by each package manager the
  /// one command knows (linux/install.sh); null on another.
  String? _adds(List<String> packages) {
    for (final (manager, adds) in const [
      ('apt-get', 'install'),
      ('dnf', 'install'),
      ('pacman', '-S'),
      ('zypper', 'install'),
    ]) {
      if (File('$root/usr/bin/$manager').existsSync()) {
        return 'sudo $manager $adds ${packages.join(' ')}';
      }
    }
    return null;
  }

  /// This Linux by its own name, as "Ubuntu".
  String get _system {
    final named = RegExp(
      '^NAME="?([^"\n]+)"?\$',
      multiLine: true,
    ).firstMatch(_read('/etc/os-release') ?? '');
    return named?.group(1) ?? 'This Linux';
  }

  /// What the system's file at [path] holds; null where it can't be read.
  String? _read(String path) {
    try {
      return File('$root$path').readAsStringSync().trim();
    } on FileSystemException {
      return null;
    }
  }

  /// [path] as the one word a shell reads it as, from `~` where it's in
  /// [home].
  String _word(String path) {
    final plain = RegExp(r'^[A-Za-z0-9_@%+=:,./-]+$');
    final home = this.home;
    if (home != null && home.isNotEmpty && path.startsWith('$home/')) {
      final rest = path.substring(home.length);
      if (plain.hasMatch(rest)) return '~$rest';
    }
    if (plain.hasMatch(path)) return path;
    return "'${path.replaceAll("'", r"'\''")}'";
  }
}

/// The notices of the WebKit beside the program at [executable] and of the
/// libraries with it, as linux/webkit/gather.sh wrote them; null for a build
/// that carries none.
String? webKitNotices(String executable) {
  final notices = '${File(executable).parent.path}/webkit/NOTICES';
  return File(notices).existsSync() ? notices : null;
}

/// The WebKit the app draws its pages with on Linux, which `main` sets there;
/// none on every other system, whose web view is its own, and in tests, unless
/// one gives it.
final linuxWebKitProvider = Provider<LinuxWebKit?>((ref) => null);

/// Why the app draws no pages here ([LinuxWebKit.refused]); null where it
/// draws them, as on every other system.
final pagesRefusedProvider = NotifierProvider<_PagesRefused, PagesRefused?>(
  _PagesRefused.new,
);

class _PagesRefused extends Notifier<PagesRefused?> {
  @override
  PagesRefused? build() {
    final refused = ref.watch(linuxWebKitProvider)?.refused;
    if (refused == null) return null;
    void told() => state = refused.value;
    refused.addListener(told);
    ref.onDispose(() => refused.removeListener(told));
    return refused.value;
  }
}
