// Drives a Linux desktop's own notifications as you would, and says what
// each step did (A405; check_calls.sh builds the app and starts this on a
// session bus of its own): a call's banner, a click on it, and its leaving
// once you answered.
//
// The desktop is GNOME with no screen, in its unsafe mode, where it runs
// what it's asked over D-Bus: where its banner is, a click there by a
// pointer of its own making, and which window has the focus. What only the
// app knows, it asks it (integration_test/system_calls.dart).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dbus/dbus.dart';

/// The check's words, as its notification says them.
const _heading = 'Observações · Ready to check';
const _title = 'Observações screen';

/// The app's window, by the name it gives GNOME.
const _app = 'ruddr';

late final Directory _folder;
var _failed = 0;
var _pictures = 0;

void _say(bool ok, String step, String saw) {
  if (!ok) _failed++;
  stdout.writeln('${ok ? 'ok' : 'NO'}  $step: $saw');
}

/// What [read] gives once it [is_] so, or as it stands after [within].
Future<T> _until<T>(
  Future<T> Function() read,
  bool Function(T) is_, {
  Duration within = const Duration(seconds: 15),
}) async {
  final watch = Stopwatch()..start();
  while (true) {
    final now = await read();
    if (is_(now) || watch.elapsed > within) return now;
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
}

/// GNOME, as it answers on the session bus.
class _Gnome {
  _Gnome(this._bus);

  final DBusClient _bus;

  late final _shell = DBusRemoteObject(
    _bus,
    name: 'org.gnome.Shell',
    path: DBusObjectPath('/org/gnome/Shell'),
  );

  Future<bool> get runs => _bus.nameHasOwner('org.gnome.Shell');

  /// What [script] gives, run in GNOME; null when it can't.
  Future<Object?> run(String script) async {
    final DBusMethodSuccessResponse reply;
    try {
      reply = await _shell.callMethod('org.gnome.Shell', 'Eval', [
        DBusString(script),
      ], replySignature: DBusSignature('bs'));
    } on DBusMethodResponseException catch (refused) {
      stderr.writeln('GNOME refused: $refused');
      return null;
    }
    final [ran, said] = reply.returnValues;
    if (!ran.asBoolean()) stderr.writeln('GNOME ran none: ${said.asString()}');
    final json = said.asString();
    return ran.asBoolean() && json.isNotEmpty ? jsonDecode(json) : null;
  }

  /// The banner that shows, once it came all the way in: its words and its
  /// middle, or none.
  Future<({String words, num x, num y})?> get banner async {
    final shown = await run('''
(() => {
  const banner = Main.messageTray._banner;
  const said = Main.messageTray._notification;
  const shown = 2; // messageTray.js's State.SHOWN
  if (!banner || !said || Main.messageTray._notificationState !== shown)
    return null;
  const [x, y] = banner.get_transformed_position();
  const [width, height] = banner.get_transformed_size();
  return {
    words: said.title + ' / ' + (said.body ?? said.bannerBodyText),
    x: x + width / 2,
    y: y + height / 2,
  };
})()''');
    return switch (shown) {
      {'words': final String words, 'x': final num x, 'y': final num y} => (
        words: words,
        x: x,
        y: y,
      ),
      _ => null,
    };
  }

  /// The words of every notification it has, its banner's and those it
  /// keeps; null when it can't say.
  Future<List<Object?>?> get kept async =>
      await run('''
Main.messageTray.getSources().flatMap(source =>
  source.notifications.map(each => each.title))''')
          as List<Object?>?;

  /// The window in front, by its app's name.
  Future<Object?> get front =>
      run('global.display.focus_window?.get_wm_class() ?? null');

  /// Puts the window in front away, as its Minimize does.
  Future<void> minimize() => run('global.display.focus_window?.minimize()');

  /// Clicks at ([x], [y]) with a pointer of its own.
  Future<void> click(num x, num y) => run('''
(() => {
  const {Clutter, GLib} = imports.gi;
  globalThis.checkPointer ??= Clutter.get_default_backend()
    .get_default_seat()
    .create_virtual_device(Clutter.InputDeviceType.POINTER_DEVICE);
  const now = () => GLib.get_monotonic_time();
  const pointer = globalThis.checkPointer;
  pointer.notify_absolute_motion(now(), $x, $y);
  pointer.notify_button(now(), Clutter.BUTTON_PRIMARY, Clutter.ButtonState.PRESSED);
  pointer.notify_button(now(), Clutter.BUTTON_PRIMARY, Clutter.ButtonState.RELEASED);
  return true;
})()''');

  Future<void> picture(String name) async {
    final number = '${++_pictures}'.padLeft(2, '0');
    try {
      await DBusRemoteObject(
        _bus,
        name: 'org.gnome.Shell.Screenshot',
        path: DBusObjectPath('/org/gnome/Shell/Screenshot'),
      ).callMethod('org.gnome.Shell.Screenshot', 'Screenshot', [
        const DBusBoolean(true),
        const DBusBoolean(false),
        DBusString('${_folder.path}/$number-$name.png'),
      ]);
    } on DBusMethodResponseException catch (refused) {
      stderr.writeln('no picture of $name: $refused');
    }
  }
}

/// The app, and what it says.
class _App {
  _App(this._process, IOSink log) {
    _process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
          log.writeln(line);
          if (line.startsWith('A405 ')) _said.add(line.substring(5));
        });
    _process.stderr.transform(utf8.decoder).listen(log.write);
  }

  final Process _process;
  final _said = StreamController<String>.broadcast();

  /// The next thing it says that starts with [start]; none within [within].
  Future<String> hear(
    String start, {
    Duration within = const Duration(seconds: 10),
  }) => _said.stream
      .firstWhere((said) => said.startsWith(start))
      .timeout(within, onTimeout: () => 'nothing said');

  Future<String> ask(String line, {String answer = 'done'}) {
    final heard = hear(answer);
    _process.stdin.writeln(line);
    return heard;
  }

  Future<String> state() => ask('state', answer: 'state');
}

Future<void> main(List<String> arguments) async {
  final [bundle, folder] = arguments;
  _folder = Directory(folder);
  final gnomeLog = File('$folder/gnome.log').openWrite();
  final appLog = File('$folder/app.log').openWrite();
  final started = <Process>[];
  final bus = DBusClient.session();
  try {
    await _check(bus, bundle, started, gnomeLog: gnomeLog, appLog: appLog);
  } finally {
    for (final process in started.reversed) {
      process.kill();
      await process.exitCode.timeout(
        const Duration(seconds: 5),
        onTimeout: () {
          process.kill(ProcessSignal.sigkill);
          return process.exitCode;
        },
      );
    }
    await bus.close();
    await gnomeLog.flush();
    await appLog.flush();
  }
  stdout.writeln(_failed == 0 ? 'every step ok' : '$_failed NO');
  exit(_failed == 0 ? 0 : 1);
}

Future<void> _check(
  DBusClient bus,
  String bundle,
  List<Process> started, {
  required IOSink gnomeLog,
  required IOSink appLog,
}) async {
  const display = 'ruddr-check';
  final shell = await Process.start('gnome-shell', [
    '--headless',
    '--wayland',
    '--no-x11',
    '--unsafe-mode',
    '--wayland-display=$display',
    '--virtual-monitor=1280x800',
  ]);
  started.add(shell);
  shell.stdout.transform(utf8.decoder).listen(gnomeLog.write);
  shell.stderr.transform(utf8.decoder).listen(gnomeLog.write);
  final gnome = _Gnome(bus);
  final runs = await _until(
    () => gnome.runs,
    (runs) => runs,
    within: const Duration(seconds: 60),
  );
  _say(runs, 'GNOME starts', runs ? 'with no screen' : 'gnome.log says why');
  if (!runs) return;

  final process = await Process.start(
    '$bundle/ruddr',
    const [],
    environment: {'WAYLAND_DISPLAY': display, 'GDK_BACKEND': 'wayland'},
  );
  started.add(process);
  final app = _App(process, appLog);
  final ready = await app.hear('ready', within: const Duration(seconds: 60));
  await gnome.run('Main.overview.hide()');
  final front = await _until(() => gnome.front, (front) => front != null);
  await gnome.picture('started');
  _say(
    ready == 'ready' && '$front'.contains(_app),
    'the app starts',
    'it says $ready, and $front is in front',
  );
  if (ready != 'ready') return;

  // 1. A call, with the app out of the way.

  await gnome.minimize();
  final away = await _until(app.state, (it) => it.contains('front=false'));
  _say(away.contains('front=false'), 'its window put away', away);
  await app.ask('call');
  final banner = await _until(() => gnome.banner, (banner) => banner != null);
  await gnome.picture('banner');
  _say(
    banner?.words == '$_heading / $_title',
    'a call shows',
    banner == null ? 'nothing shows' : 'it says ${banner.words}',
  );

  // 2. A click on it.

  if (banner == null) {
    _say(false, 'a click on it', "there's no banner to click");
  } else {
    await gnome.click(banner.x, banner.y);
    final opened = await _until(
      app.state,
      (it) => it.contains('chat=the-check check=open front=true'),
    );
    final front = await gnome.front;
    await gnome.picture('opened');
    _say(
      away.contains('chat=another') &&
          opened.contains('chat=the-check check=open front=true') &&
          '$front'.contains(_app),
      'a click on it',
      'from $away to $opened, with $front in front',
    );
    final kept = await gnome.kept;
    _say(
      kept != null && kept.isEmpty,
      'nothing is left to say after the click',
      switch (kept) {
        null => "GNOME can't say what it keeps",
        [] => 'GNOME keeps none',
        _ => 'GNOME keeps $kept',
      },
    );
  }

  // 3. A second call, which leaves once it's answered elsewhere.

  await gnome.minimize();
  await _until(app.state, (it) => it.contains('front=false'));
  await app.ask('call');
  final again = await _until(
    () => gnome.kept,
    (kept) => kept?.contains(_heading) ?? false,
  );
  await gnome.picture('again');
  await app.ask('answer');
  final left = await _until(
    () => gnome.kept,
    (kept) => kept != null && !kept.contains(_heading),
  );
  await gnome.picture('answered');
  _say(
    (again?.contains(_heading) ?? false) &&
        left != null &&
        !left.contains(_heading),
    'answered elsewhere, it leaves',
    "GNOME kept $again, then ${left ?? "couldn't say"}",
  );
}
